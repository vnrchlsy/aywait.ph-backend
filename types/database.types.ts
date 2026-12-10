
export type Json = string | number | boolean | null | { [key: string]: Json | undefined } | Json[]

export type Database = {
  
  "graphql_public": {
          Tables: {
            [_ in never]: never
          }
          Views: {
            [_ in never]: never
          }
          Functions: {
            "graphql":
{ Args: { "extensions"?: Json,"operationName"?: string,"query"?: string,"variables"?: Json }; Returns: Json
                           }
          }
          Enums: {
            [_ in never]: never
          }
          CompositeTypes: {
            [_ in never]: never
          }
        },"public": {
          Tables: {
            "dispute_codes": {
                  Row: {
                    "attempts": number,"code_hash": string,"created_at": string | null,"email": string,"expires_at": string,"id": string,"used_at": string | null,"verified_at": string | null
                  }
                  ComputedFields: never
                  Insert: {
                    "attempts"?: number,"code_hash": string,"created_at"?: string | null,"email": string,"expires_at": string,"id"?: string,"used_at"?: string | null,"verified_at"?: string | null
                  }
                  Update: {
                    "attempts"?: number,"code_hash"?: string,"created_at"?: string | null,"email"?: string,"expires_at"?: string,"id"?: string,"used_at"?: string | null,"verified_at"?: string | null
                  }
                  Relationships: [
                    
                  ]
                },"profiles": {
                  Row: {
                    "created_at": string | null,"id": string,"role": Database["public"]['Enums']["user_role"]
                  }
                  ComputedFields: never
                  Insert: {
                    "created_at"?: string | null,"id": string,"role"?: Database["public"]['Enums']["user_role"]
                  }
                  Update: {
                    "created_at"?: string | null,"id"?: string,"role"?: Database["public"]['Enums']["user_role"]
                  }
                  Relationships: [
                    
                  ]
                },"reports": {
                  Row: {
                    "admin_note": string | null,"area": string | null,"categories": (Database["public"]['Enums']["report_category"])[],"contested_at": string | null,"created_at": string,"evidence_path": string | null,"id": string,"incident_date": string,"incident_time": string | null,"plate": string,"plate_display": string,"platform": Database["public"]['Enums']["platform"],"reviewed_at": string | null,"reviewed_by": string | null,"source_site": Database["public"]['Enums']["source_site"] | null,"source_type": Database["public"]['Enums']["source_type"],"source_url": string | null,"status": Database["public"]['Enums']["report_status"],"submitted_by": string | null,"summary": string,"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "admin_note"?: string | null,"area"?: string | null,"categories": (Database["public"]['Enums']["report_category"])[],"contested_at"?: string | null,"created_at"?: string,"evidence_path"?: string | null,"id"?: string,"incident_date": string,"incident_time"?: string | null,"plate": string,"plate_display": string,"platform": Database["public"]['Enums']["platform"],"reviewed_at"?: string | null,"reviewed_by"?: string | null,"source_site"?: Database["public"]['Enums']["source_site"] | null,"source_type": Database["public"]['Enums']["source_type"],"source_url"?: string | null,"status"?: Database["public"]['Enums']["report_status"],"submitted_by"?: string | null,"summary": string,"updated_at"?: string
                  }
                  Update: {
                    "admin_note"?: string | null,"area"?: string | null,"categories"?: (Database["public"]['Enums']["report_category"])[],"contested_at"?: string | null,"created_at"?: string,"evidence_path"?: string | null,"id"?: string,"incident_date"?: string,"incident_time"?: string | null,"plate"?: string,"plate_display"?: string,"platform"?: Database["public"]['Enums']["platform"],"reviewed_at"?: string | null,"reviewed_by"?: string | null,"source_site"?: Database["public"]['Enums']["source_site"] | null,"source_type"?: Database["public"]['Enums']["source_type"],"source_url"?: string | null,"status"?: Database["public"]['Enums']["report_status"],"submitted_by"?: string | null,"summary"?: string,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "reports_reviewed_by_fkey"
      columns: ["reviewed_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "reports_submitted_by_fkey"
      columns: ["submitted_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    }
                  ]
                },"review_requests": {
                  Row: {
                    "admin_note": string | null,"contact_email": string,"created_at": string,"id": string,"message": string | null,"plate": string,"proof_path": string | null,"reason": Database["public"]['Enums']["review_reason"],"report_id": string | null,"resolved_at": string | null,"resolved_by": string | null,"status": Database["public"]['Enums']["review_status"]
                  }
                  ComputedFields: never
                  Insert: {
                    "admin_note"?: string | null,"contact_email": string,"created_at"?: string,"id"?: string,"message"?: string | null,"plate": string,"proof_path"?: string | null,"reason": Database["public"]['Enums']["review_reason"],"report_id"?: string | null,"resolved_at"?: string | null,"resolved_by"?: string | null,"status"?: Database["public"]['Enums']["review_status"]
                  }
                  Update: {
                    "admin_note"?: string | null,"contact_email"?: string,"created_at"?: string,"id"?: string,"message"?: string | null,"plate"?: string,"proof_path"?: string | null,"reason"?: Database["public"]['Enums']["review_reason"],"report_id"?: string | null,"resolved_at"?: string | null,"resolved_by"?: string | null,"status"?: Database["public"]['Enums']["review_status"]
                  }
                  Relationships: [
                    {
      foreignKeyName: "review_requests_report_id_fkey"
      columns: ["report_id"]
isOneToOne: false
      referencedRelation: "public_reports"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "review_requests_report_id_fkey"
      columns: ["report_id"]
isOneToOne: false
      referencedRelation: "reports"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "review_requests_resolved_by_fkey"
      columns: ["resolved_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    }
                  ]
                }
          }
          Views: {
            "plate_summary": {
                  Row: {
                    "category_counts": Json | null,"last_incident_date": string | null,"plate": string,"plate_display": string | null,"report_count": number | null
                  }
                  ComputedFields: never
                  Relationships: [
                    
                  ]
                },"public_reports": {
                  Row: {
                    "area": string | null,"categories": (Database["public"]['Enums']["report_category"])[],"created_at": string,"id": string,"incident_date": string,"incident_time": string | null,"plate": string,"plate_display": string,"platform": Database["public"]['Enums']["platform"],"source_site": Database["public"]['Enums']["source_site"] | null,"source_type": Database["public"]['Enums']["source_type"],"source_url": string | null,"summary": string
                  }
                  ComputedFields: never
                  Insert: {
                           "area"?: string | null,"categories"?: (Database["public"]['Enums']["report_category"])[] | null,"created_at"?: string | null,"id"?: string | null,"incident_date"?: string | null,"incident_time"?: string | null,"plate"?: string | null,"plate_display"?: string | null,"platform"?: Database["public"]['Enums']["platform"] | null,"source_site"?: Database["public"]['Enums']["source_site"] | null,"source_type"?: Database["public"]['Enums']["source_type"] | null,"source_url"?: string | null,"summary"?: string | null
                         }
                        Update: {
                           "area"?: string | null,"categories"?: (Database["public"]['Enums']["report_category"])[] | null,"created_at"?: string | null,"id"?: string | null,"incident_date"?: string | null,"incident_time"?: string | null,"plate"?: string | null,"plate_display"?: string | null,"platform"?: Database["public"]['Enums']["platform"] | null,"source_site"?: Database["public"]['Enums']["source_site"] | null,"source_type"?: Database["public"]['Enums']["source_type"] | null,"source_url"?: string | null,"summary"?: string | null
                         }
                        Relationships: [
                    
                  ]
                }
          }
          Functions: {
            "check_dispute_code":
{ Args: { "p_code_hash": string,"p_email": string }; Returns: boolean
                           },
"create_dispute_code":
{ Args: { "p_code_hash": string,"p_email": string }; Returns: undefined
                           },
"is_admin":
{ Args: Record<PropertyKey, never>; Returns: boolean
                           },
"normalize_plate":
{ Args: { "": string }; Returns: string
                           },
"remove_report":
{ Args: { "p_id": string,"p_note"?: string }; Returns: {
              "contact_email": string,"plate": string
            }[]
                           },
"resolve_dispute":
{ Args: { "p_id": string,"p_note"?: string,"p_outcome": string }; Returns: {
              "contact_email": string,"outcome": string,"plate": string,"report_moved": boolean
            }[]
                           },
"submit_dispute":
{ Args: { "p_email": string,"p_message"?: string,"p_proof_path"?: string,"p_reason": Database["public"]['Enums']["review_reason"],"p_report_id": string }; Returns: string
                           }
          }
          Enums: {
            "platform": "move_it"|"angkas"|"joyride"|"grab"|"green_gsm"|"other","report_category": "harassment"|"reckless_driving"|"route_deviation"|"unsafe_gear"|"overcharging"|"other","report_status": "pending"|"verified"|"contested"|"archived","review_reason": "wrong_plate"|"false_report"|"other"|"new_owner"|"borrowed_vehicle"|"cleared_by_platform"|"unredacted_pii","review_status": "open"|"kept"|"removed","source_site": "facebook"|"tiktok"|"reddit"|"other","source_type": "verified_booking"|"public_post","user_role": "passenger"|"admin"
          }
          CompositeTypes: {
            [_ in never]: never
          }
        }
}

type DatabaseWithoutInternals = Omit<Database, '__InternalSupabase'>

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
  ? (DefaultSchema["Tables"] & DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
      Row: infer R
    }
    ? R
    : never
  : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
  ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
      Insert: infer I
    }
    ? I
    : never
  : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
  ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
      Update: infer U
    }
    ? U
    : never
  : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never = never
> = DefaultSchemaEnumNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
  ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
  : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never = never
> = PublicCompositeTypeNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
  ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
  : never

export const Constants = {
  "graphql_public": {
          Enums: {
            
          }
        },"public": {
          Enums: {
            "platform": ["move_it", "angkas", "joyride", "grab", "green_gsm", "other"],"report_category": ["harassment", "reckless_driving", "route_deviation", "unsafe_gear", "overcharging", "other"],"report_status": ["pending", "verified", "contested", "archived"],"review_reason": ["wrong_plate", "false_report", "other", "new_owner", "borrowed_vehicle", "cleared_by_platform", "unredacted_pii"],"review_status": ["open", "kept", "removed"],"source_site": ["facebook", "tiktok", "reddit", "other"],"source_type": ["verified_booking", "public_post"],"user_role": ["passenger", "admin"]
          }
        }
} as const
